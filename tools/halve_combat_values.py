"""One-off authored rebalance. Refuses a second application; keeps field-level evidence."""
import argparse
import hashlib
import json
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
AUDIT = ROOT / 'docs/sources/combat-values-halving.json'
REPORT = ROOT / 'docs/combat-values-halving.md'

def half(value):
    return math.floor(value / 2 + .5)

def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))

def locate(obj, parts):
    for part in parts:
        obj = obj[part]
    return obj

def check(audit):
    for name, data in audit['files'].items():
        obj = read(ROOT / name)
        for change in data['changes']:
            assert locate(obj, change['path']) == change['after'], (name, change)
    for name, data in audit.get('text_files', {}).items():
        assert hashlib.sha256((ROOT/name).read_bytes()).hexdigest() == data['after_sha256'], name
    library = read(ROOT/'data/cultivation_library.json')
    details = read(ROOT/'data/ui/technique_spell_details.json')
    for spell in library['spells']:
        costs = re.findall(r'消耗(\d+)灵力', ' '.join(details[spell['id']]['core_points']))
        assert len(costs) == 1 and int(costs[0]) == spell['spirit_cost'], (spell['id'],costs)
    print('PASS: all authored rebalance fields match the recorded result')

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--apply', action='store_true')
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    if args.check:
        check(read(AUDIT)); return
    if AUDIT.exists():
        raise SystemExit('Already applied: use --check; refusing to halve twice.')
    audit = {'date':'2026-11-14', 'rounding':'floor(value / 2 + 0.5)',
             'scope':'weapons, armor, artifact restoration, both-side item/spell costs, enemy resources including organ bonuses',
             'files':{}, 'text_files':{}, 'enhancement_attributes':{}}
    staged = {}
    summaries = []

    def edit_file(path, mutate):
        original = path.read_bytes()
        obj = json.loads(original.decode('utf-8-sig'))
        changes = []
        def put(parts, value):
            parent = locate(obj, parts[:-1]); key = parts[-1]
            before = parent[key]
            if before != value:
                changes.append({'path':parts, 'before':before, 'after':value})
                parent[key] = value
        def scale(parts):
            value = locate(obj, parts)
            assert isinstance(value, (int, float)) and not isinstance(value, bool) and value >= 0
            put(parts, half(value))
        mutate(obj, put, scale)
        if changes:
            relative = path.relative_to(ROOT).as_posix()
            audit['files'][relative] = {'before_sha256':hashlib.sha256(original).hexdigest(), 'changes':changes}
            staged[path] = json.dumps(obj, ensure_ascii=False, indent=2) + '\n'

    def item(r, prefix, put, scale, organ=False):
        category = r.get('category', r.get('type'))
        weapon = category == 'weapon' and r.get('quality') in ['下品','凡品']
        armor = category == 'armor' or organ or r.get('armor_capacity',0) > 0
        for key in ['base_stamina_cost','stamina_cost','spirit_cost']:
            if key in r: scale(prefix+[key])
        if weapon and 'base_damage' in r: scale(prefix+['base_damage'])
        if armor:
            for key in ['armor_capacity','armor_gain']:
                if key in r: scale(prefix+[key])
        for i,e in enumerate(r.get('effects',[])):
            kind = e.get('effect','')
            if 'value' not in e: continue
            if (weapon and kind == 'damage') or kind == 'restore_armor' or (category == 'artifact' and kind in ['restore','restore_capped','restore_over_time']):
                scale(prefix+['effects',i,'value'])
        if category == 'armor' and r.get('link_reward'):
            for key in ['capacity','recovery']:
                if key in r['link_reward']: scale(prefix+['link_reward',key])
            if 'equipment_note' in r:
                note = re.sub(r'(护甲上限\+|护甲回复\+)(\d+)', lambda m:m[1]+str(half(int(m[2]))), r['equipment_note'])
                put(prefix+['equipment_note'],note)
        if organ:
            for key in r.get('combat',{}).get('resource_bonuses',{}):
                scale(prefix+['combat','resource_bonuses',key])
            periodic = r.get('combat',{}).get('periodic_restore',{}).get('resources',{})
            if 'armor' in periodic: scale(prefix+['combat','periodic_restore','resources','armor'])
        if r.get('training'):
            for key in ['description','quest_description','unlocked_description']:
                if key in r:
                    put(prefix+[key],re.sub(r'消耗\d+体力',f"消耗{r['base_stamina_cost']}体力",r[key]))

    def inventory(obj,put,scale):
        for i,r in enumerate(obj):
            before = json.loads(json.dumps(r))
            item(r,[i],put,scale)
            if r != before: summaries.append({'kind':r['category'],'name':r['name'],'quality':r.get('quality',''),'id':r['id'],'before':before,'after':json.loads(json.dumps(r))})
    edit_file(ROOT/'data/maps/inventory_items.json',inventory)
    for path in sorted((ROOT/'data/items').glob('*.json')):
        raw=read(path)
        # Test-only fixtures are not published game balance.
        if 'test' in raw.get('tags',[]) or path.name.startswith('test_'): continue
        edit_file(path,lambda obj,put,scale:item(obj,[],put,scale,obj['id'].startswith('base.organ.')))
    for path in sorted((ROOT/'data/enemies').glob('*.json')):
        if read(path)['id'].startswith('base.test.'): continue
        def enemy(obj,put,scale):
            before=json.loads(json.dumps(obj))
            for key in ['max_hp','max_stamina','max_spirit','innate_armor_capacity','initial_armor']:
                if key in obj: scale([key])
            summaries.append({'kind':'enemy','name':obj['name'],'id':obj['id'],'before':before,'after':json.loads(json.dumps(obj))})
        edit_file(path,enemy)
    def library(obj,put,scale):
        for i,spell in enumerate(obj['spells']):
            for key in ['stamina_cost','spirit_cost']:
                if key in spell: scale(['spells',i,key])
    edit_file(ROOT/'data/cultivation_library.json',library)
    def spell_text(obj,put,scale):
        for id,detail in obj.items():
            for i,line in enumerate(detail.get('core_points',[])):
                new=re.sub(r'(消耗)(\d+)(灵力|体力)',lambda m:m[1]+str(half(int(m[2])))+m[3],line)
                put([id,'core_points',i],new)
    edit_file(ROOT/'data/ui/technique_spell_details.json',spell_text)
    def recipes(obj,put,scale):
        for id,recipe in obj['recipes'].items():
            for i,stage in enumerate(recipe['stages']):
                for key in stage['attributes']:
                    scale(['recipes',id,'stages',i,'attributes',key])
    edit_file(ROOT/'data/equipment/enhancement_recipes.json',recipes)

    old=read(ROOT/'docs/sources/enhancement-preprocessed.json')
    for r in old['rows']:
        attrs={}
        for a in r['attributes']:
            apply = r['category'] in ['weapon','armor'] or a['key'] in ['base_stamina_cost','armor_capacity'] or a['label'].startswith('恢复')
            attrs[a['key']] = [half(v) if v is not None and apply else v for v in a['values']]
        audit['enhancement_attributes'][r['id']] = attrs
    audit['item_summaries'] = summaries
    for path, text in staged.items():
        audit['files'][path.relative_to(ROOT).as_posix()]['after_sha256'] = hashlib.sha256(text.encode('utf-8')).hexdigest()
    source = ROOT/'output/imagegen/七系功法_56项法术文案.md'
    raw = source.read_bytes()
    text = raw.decode('utf-8-sig')
    revised = re.sub(r'(消耗)(\d+)(灵力|体力)',lambda m:m[1]+str(half(int(m[2])))+m[3],text)
    if revised != text:
        staged[source] = revised
        audit['text_files'][source.relative_to(ROOT).as_posix()] = {'before_sha256':hashlib.sha256(raw).hexdigest(),'after_sha256':hashlib.sha256(revised.encode('utf-8')).hexdigest()}
    print(f"Prepared {len(staged)} files, {sum(len(x['changes']) for x in audit['files'].values())} changed fields")
    if not args.apply: return
    for path,text in staged.items():path.write_text(text,encoding='utf-8',newline='')
    AUDIT.write_text(json.dumps(audit,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    lines=['# 本轮数值减半对照','', '2026-11-14。运行基础数据已更新；首次／二次强化草案同步缩放，凡品强化值继续留空。数值除以2后四舍五入（0.5向上取整），CD、比例、状态层数不随之减半。', '',
           '敌方器官提供的三维上限加成同时减半；下表敌人显示基础三维，最终三维须加减半后的器官加成。怪物招式伤害、非护甲的器官恢复、丹药恢复和法术伤害不在本次缩放范围。', '',
           '[逐字段审计](sources/combat-values-halving.json) · [强化属性与材料表](enhancement-batch-preprocess.md)', '']
    labels={'base_damage':'伤害','base_stamina_cost':'耗体','spirit_cost':'耗灵','armor_capacity':'护甲上限','armor_gain':'回甲'}
    for quality in ['凡品','下品']:
        lines += [f'## {quality}装备基础属性', '', '| 物品 | 类型 | 本轮变化（减半前→后） |','|---|---|---|']
        for r in summaries:
            if r.get('quality')!=quality or r['kind'] not in ['weapon','armor','artifact']:continue
            before,after=r['before'],r['after']; changes=[]
            for key,label in labels.items():
                if before.get(key)!=after.get(key):changes.append(f'{label} {before[key]}→{after[key]}')
            for i,e in enumerate(before.get('effects',[])):
                if e.get('effect','').startswith('restore') and e.get('value') != after['effects'][i].get('value'):
                    resource={'hp':'气血','stamina':'体力','spirit':'灵力'}.get(e.get('resource'), '护甲')
                    if e['effect']=='restore_armor' and 'armor_gain' in after:continue
                    changes.append(f"恢复{resource} {e['value']}→{after['effects'][i]['value']}")
            label = {'weapon':'武器','armor':'防具','artifact':'法器'}[r['kind']]
            lines.append(f"| {r['name']} | {label} | {'；'.join(changes) or '本项数值取整后不变'} |")
    lines += ['', '## 怪物与灵物基础三维', '', '| 名称 | 气血 | 体力 | 灵力 |','|---|---|---|---|']
    for r in summaries:
        if r['kind']=='enemy':lines.append('| '+r['name']+' | '+' | '.join(f"{r['before'].get(k,0)}→{r['after'].get(k,0)}" for k in ['max_hp','max_stamina','max_spirit'])+' |')
    REPORT.write_text('\n'.join(lines)+'\n',encoding='utf-8')
    check(audit)

if __name__ == '__main__':main()
