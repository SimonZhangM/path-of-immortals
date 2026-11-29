"""One-time, reviewed herb placement. Preserve existing curves when inserting nodes."""
import copy
import json
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'docs/sources/herb-nodes-20261128'
BACKUP = ROOT / 'artifacts/herb-nodes-20261128/before'
OUT.mkdir(parents=True, exist_ok=True)
BACKUP.mkdir(parents=True, exist_ok=True)
if (OUT / 'placements.json').exists():
    raise SystemExit('Already applied; do not overwrite subsequent edits.')

def read(p): return p.read_text(encoding='utf-8-sig')
def write(p, s):
    if p.exists():
        target = BACKUP / p.relative_to(ROOT)
        target.parent.mkdir(parents=True, exist_ok=True)
        if not target.exists(): shutil.copy2(p, target)
    p.write_text(s, encoding='utf-8')
def save(p, obj): write(p, json.dumps(obj, ensure_ascii=False, indent=2)+'\n')
def load(p): return json.loads(read(p))
def point_block(s, n):
    return re.search(r'\[node name="N%02d" type="Sprite2D" parent="Points"\].*?(?=\[node name="N\d+" type="Sprite2D" parent="Points"\]|\Z)' % n, s, re.S).group()
def points(s, curve):
    block = re.search(r'\[sub_resource type="Curve2D" id="Curve_%d"\].*?(?=\[)' % curve, s, re.S).group()
    vals = [float(x) for x in re.search(r'PackedVector2Array\((.*?)\)', block).group(1).split(',')]
    return [[vals[i:i+2], vals[i+2:i+4], vals[i+4:i+6]] for i in range(0,len(vals),6)]
def curve_block(n, ps):
    vals = ', '.join(f'{v:.6f}' for p in ps for pair in p for v in pair)
    return f'[sub_resource type="Curve2D" id="Curve_{n}"]\nbake_interval = 4.0\n_data = {{\n"points": PackedVector2Array({vals})\n}}\npoint_count = {len(ps)}\n\n'
def route_block(area,n,a,b):
    return f'[node name="R{n:02d}_N{a:02d}_N{b:02d}" type="Path2D" parent="Routes"]\ncurve = SubResource("Curve_{n}")\nscript = ExtResource("route")\nroute_id = "base.map.quyu.{area}.route.r{n:02d}"\nstart_point = NodePath("../../Points/N{a:02d}")\nend_point = NodePath("../../Points/N{b:02d}")\n\n'
def add_route(s,area,n,a,b,ps):
    s=s.replace('[node ',curve_block(n,ps)+'[node ',1)
    return s.replace('[node name="Points"',route_block(area,n,a,b)+'[node name="Points"',1)
def add_node(s,area,n,name,pos,template):
    block=point_block(s,template)
    block=block.replace(f'N{template:02d}',f'N{n:02d}').replace(f'.n{template:02d}"',f'.n{n:02d}"')
    block=re.sub(r'position = Vector2\([^\n]+',f'position = Vector2({pos[0]:.6f}, {pos[1]:.6f})',block,count=1)
    block=re.sub(r'location_note = "[^"]*"',f'location_note = "{name}"',block,count=1)
    return s.rstrip()+'\n\n'+block.rstrip()+'\n'
def mix(a,b,t): return [a[k]*(1-t)+b[k]*t for k in (0,1)]
def add(a,b): return [a[k]+b[k] for k in (0,1)]
def sub(a,b): return [a[k]-b[k] for k in (0,1)]
def bez(ps,i,t):
    a=ps[i][2]; b=add(a,ps[i][1]); d=ps[i+1][2]; c=add(d,ps[i+1][0])
    ab=mix(a,b,t); bc=mix(b,c,t); cd=mix(c,d,t)
    abc=mix(ab,bc,t); bcd=mix(bc,cd,t)
    return ab,cd,abc,bcd,mix(abc,bcd,t)
def split_route(s,area,n,a,b,new_n,new_r,target):
    ps=points(s,n)
    _,i,t=min((sum((bez(ps,i,j/1000)[4][k]-target[k])**2 for k in (0,1)),i,j/1000) for i in range(len(ps)-1) for j in range(1,1000))
    ab,cd,abc,bcd,p=bez(ps,i,t)
    left=copy.deepcopy(ps[:i+1]); right=copy.deepcopy(ps[i+1:])
    left[-1][1]=sub(ab,left[-1][2]); left.append([sub(abc,p),[0,0],p])
    right[0][0]=sub(cd,right[0][2]); right.insert(0,[[0,0],sub(bcd,p),p])
    s=re.sub(r'\[sub_resource type="Curve2D" id="Curve_%d"\].*?(?=\[)'%n,lambda _:curve_block(n,left),s,count=1,flags=re.S)
    s=re.sub(r'\[node name="R%02d_[^"]*" type="Path2D" parent="Routes"\].*?(?=\[)'%n,lambda _:route_block(area,n,a,new_n),s,count=1,flags=re.S)
    return add_route(s,area,new_r,new_n,b,right),p,left,right
def branch(points):
    ps=[]
    for i,p in enumerate(points):
        tan=[(points[min(i+1,len(points)-1)][k]-points[max(0,i-1)][k])/8 for k in (0,1)]
        ps.append([[-v for v in tan] if i else [0,0],tan if i<len(points)-1 else [0,0],p])
    return ps

layouts={a:read(ROOT/f'scenes/maps/{a}_layout.tscn') for a in ['diecuifeng','qinglanshandao','xiyuanyaopo','qingheyuan','qingshizhen']}
layouts['diecuifeng'],p1,left,right=split_route(layouts['diecuifeng'],'diecuifeng',2,2,3,34,36,[719,1180])
layouts['diecuifeng']=add_node(layouts['diecuifeng'],'diecuifeng',34,'石阶花径',p1,31)
plan_path=ROOT/'docs/sources/diecuifeng-route-plan-20261109.json'; plan=load(plan_path)
plan['nodes'].append({'number':34,'position':p1,'kind':'herb','name':'石阶花径','enemy_name':''})
def plan_route(a,b,ps): return {'from':a,'to':b,'via':[p[2] for p in ps[1:-1]],'handles': [{'in':p[0],'out':p[1]} for p in ps]}
plan['routes'][1]=plan_route(2,34,left); plan['routes'].append(plan_route(34,3,right)); save(plan_path,plan)
branch_specs=[(34,7,'瀑畔芝隙',[[880,401],[851,379],[826,355],[822,327],[804,300],[778,284]]),(35,16,'松根石隙',[[1064,1198],[1120,1193],[1180,1182],[1247,1168]])]
plan_path=ROOT/'docs/sources/qinglanshandao-route-plan-20261117.json';plan=load(plan_path)
for n,start,name,pts in branch_specs:
    layouts['qinglanshandao']=add_route(layouts['qinglanshandao'],'qinglanshandao',n,start,n,branch(pts))
    layouts['qinglanshandao']=add_node(layouts['qinglanshandao'],'qinglanshandao',n,name,pts[-1],24)
    plan['nodes'].append({'number':n,'position':pts[-1],'kind':'herb','name':name})
    plan['routes'].append({'number':n,'from':start,'to':n,'points':pts})
for n in plan['nodes']:
    if n['number']==24: n['name']='望海岚坡'
save(plan_path,plan)
layouts['xiyuanyaopo'],p4,_,_=split_route(layouts['xiyuanyaopo'],'xiyuanyaopo',17,17,18,20,19,[2264,752])
layouts['xiyuanyaopo']=add_node(layouts['xiyuanyaopo'],'xiyuanyaopo',20,'溪畔紫果丛',p4,18)

specs=[('diecuifeng',34,'baisuihua','白穗花','石阶花径','新增／N02—N34—N03',p1),('diecuifeng',31,'qingsuizhi','青髓芝','松荫芝坡','替换苦艾叶',None),('qinglanshandao',34,'shiruzhi','石乳芝','瀑畔芝隙','新增／N07—N34',[778,284]),('qinglanshandao',24,'huilanye','回岚叶','望海岚坡','替换苦艾叶',None),('qinglanshandao',35,'yanjiegen','岩节根','松根石隙','新增／N16—N35',[1247,1168]),('qingheyuan',17,'ningluhua','凝露花','田畔草丛','替换止血草',None),('xiyuanyaopo',20,'fuzhangguo','伏瘴果','溪畔紫果丛','新增／N17—N20—N18',p4),('qingshizhen',22,'chixushen','赤须参','篱畔参圃','原植物点新增采集事件',None)]
placements=[]
for area,n,code,name,title,change,pos in specs:
    path=ROOT/f'data/map_events/{area}_gathering_n{n:02d}.json'
    if path.exists():
        event=load(path); old_item=event['item_id']
        # Popup art/copy is explicitly handed off to another thread.
    else:
        event={'id':f'base.map_event.{area}.gathering_n{n:02d}','type':'gathering','point_id':f'base.map.quyu.{area}.point.n{n:02d}','trigger':'arrival','presentation':{},'reward_prefix':f'base.map_reward.{area}.gathering_n{n:02d}'}
        old_item=None
    event.update(title=title,item_id=f'base.material.{code}');save(path,event)
    mp=ROOT/f'data/maps/{area}.json'; data=load(mp); ref='res://'+path.relative_to(ROOT).as_posix()
    if ref not in data['event_files']: data['event_files'].append(ref);save(mp,data)
    block=point_block(layouts[area],n); changed=re.sub(r'location_note = "[^"]*"',f'location_note = "{title}"',block,count=1)
    layouts[area]=layouts[area].replace(block,changed,1)
    if pos is None: pos=[float(v) for v in re.search(r'position = Vector2\(([^)]+)\)',block).group(1).split(',')]
    placements.append({'area':area,'node':f'N{n:02d}','item_id':event['item_id'],'name':name,'title':title,'change':change,'position':pos,'event_file':path.relative_to(ROOT).as_posix(),'previous_item':old_item,'popup_status':'pending_other_thread','current_presentation':event['presentation']})
for area,s in layouts.items():
    steps=s.count('[ext_resource ')+s.count('[sub_resource ')+1
    s=re.sub(r'load_steps=\d+',f'load_steps={steps}',s,count=1)
    write(ROOT/f'scenes/maps/{area}_layout.tscn',s)
herbs_path=ROOT/'data/maps/herbs.json'; herbs=load(herbs_path)
names={'diecuifeng':'叠翠峰','qinglanshandao':'青岚山道','qingheyuan':'青禾原','xiyuanyaopo':'西源药坡','qingshizhen':'青石镇'}
for h in herbs:
    for p in placements:
        if h['id']==p['item_id']: h['source_location']=f"{names[p['area']]}{p['node']}·{p['title']}"
save(herbs_path,herbs)
save(OUT/'placements.json',{'date':'2026-11-28','status':'nodes_integrated_popups_pending','placements':placements,'curve_policy':'existing road curves split with de Casteljau; old IDs retained on first section','yield_policy':'existing shared gathering methods and tool bonuses unchanged'})
print(json.dumps(placements,ensure_ascii=False,indent=2))
