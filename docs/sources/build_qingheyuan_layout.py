"""Rebuild Qingheyuan from the user's marked route and event positions."""
import argparse, json, re
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--output', type=Path, default=ROOT/'scenes/maps/qingheyuan_layout.tscn')
args = parser.parse_args()
plan = json.loads((ROOT/'docs/sources/qingheyuan-route-plan-annotated-20261119.json').read_text(encoding='utf-8'))
parts = ['[gd_scene load_steps=1 format=3]\n\n']
resources = {'bg':('Texture2D','assets/map-quyu-qingheyuan.webp'),'dot':('Texture2D','assets/map-dot.webp'),'point':('Script','scripts/map/map_route_point.gd'),'route':('Script','scripts/map/map_route.gd'),'square':('Texture2D','assets/map-dot5.webp'),'exit':('Texture2D','assets/map-icon-likai-zuo.webp'),'exit_right':('Texture2D','assets/map-icon-likai-you.webp')}
resources.update({key:('Texture2D','assets/'+name+'.webp') for key,name in {'hex':'mapdot2','diamond':'mapdot1','plant':'map-zhiwu','ore':'map-kuangshi','chest':'map-baoxiang'}.items()})
for key,(kind,path) in resources.items():
    parts.append(f'[ext_resource type="{kind}" path="res://{path}" id="{key}"]\n\n')
for key,rect in [('square','37, 44, 288, 280'),('exit','15, 19, 270, 272'),('exit_right','15, 19, 270, 272'),('hex','31, 19, 302, 330'),('diamond','11, 16, 346, 341'),('plant','12, 13, 280, 274'),('ore','19, 8, 258, 284'),('chest','5, 57, 289, 225')]:
    parts.append(f'[sub_resource type="AtlasTexture" id="Atlas_{key}"]\natlas = ExtResource("{key}")\nregion = Rect2({rect})\n\n')
for num,r in enumerate(plan['routes'],1):
    values=[]
    pts=r['points']
    for i,p in enumerate(pts):
        before,after=pts[max(0,i-1)],pts[min(len(pts)-1,i+1)]
        tangent=[(after[k]-before[k])/8 for k in (0,1)]
        incoming, outgoing = r['handles'][i] if 'handles' in r else (([-v for v in tangent] if i else [0,0]), (tangent if i<len(pts)-1 else [0,0]))
        values += incoming + outgoing + p
    packed=', '.join(f'{v:.4f}' for v in values)
    parts.append(f'[sub_resource type="Curve2D" id="Curve_{num}"]\nbake_interval = 4.0\n_data = {{\n"points": PackedVector2Array({packed})\n}}\npoint_count = {len(pts)}\n\n')
parts.append('[node name="QingheyuanLayout" type="Node2D"]\ntexture_filter = 4\n\n[node name="Background" type="Sprite2D" parent="."]\ntexture = ExtResource("bg")\ncentered = false\nmetadata/_edit_lock_ = true\n\n[node name="Routes" type="Node2D" parent="."]\n\n')
for num,r in enumerate(plan['routes'],1):
    a,b=r['from'],r['to']
    parts.append(f'[node name="R{num:02d}_N{a:02d}_N{b:02d}" type="Path2D" parent="Routes"]\ncurve = SubResource("Curve_{num}")\nscript = ExtResource("route")\nroute_id = "base.map.quyu.qingheyuan.route.r{num:02d}"\nstart_point = NodePath("../../Points/N{a:02d}")\nend_point = NodePath("../../Points/N{b:02d}")\n\n')
parts.append('[node name="Points" type="Node2D" parent="."]\n\n')
for n in plan['nodes']:
    i=n['number']; x,y=n['position']
    parts.append(f'[node name="N{i:02d}" type="Sprite2D" parent="Points"]\nposition = Vector2({x}, {y})\nscale = Vector2(0.224, 0.224)\ntexture = ExtResource("dot")\nscript = ExtResource("point")\npoint_id = "base.map.quyu.qingheyuan.point.n{i:02d}"\nlocation_note = "{n["name"]}"\n\n')
    if n['kind'] in ['exit','exit_right']:
        icon=n['kind']
        parts.append(f'[node name="Sign" type="Sprite2D" parent="Points/N{i:02d}"]\nposition = Vector2(0, -223.928571)\nscale = Vector2(0.95663265, 0.95663265)\ntexture = SubResource("Atlas_square")\n\n[node name="LocationIcon" type="Sprite2D" parent="Points/N{i:02d}/Sign"]\nscale = Vector2(0.820143885, 0.820143885)\ntexture = SubResource("Atlas_{icon}")\n\n')
    elif n['kind'] in ['chest','herb','ore']:
        scene,num = {'chest':('diecuifeng',8),'herb':('diecuifeng',31),'ore':('xiyuanyaopo',10)}[n['kind']]
        reference=(ROOT/f'scenes/maps/{scene}_layout.tscn').read_text(encoding='utf-8')
        block=re.search(r'\[node name="N%02d" type="Sprite2D" parent="Points"\].*?(?=\[node name="N\d+" type="Sprite2D" parent="Points"\]|\Z)' % num,reference,re.S).group()
        block=block[block.index('[node name="Sign"'):]
        parts.append(re.sub(r'Points/N\d+',f'Points/N{i:02d}',block).rstrip()+'\n\n')
text=''.join(parts)
text=re.sub(r'load_steps=\d+',f'load_steps={text.count("[ext_resource ")+text.count("[sub_resource ")+1}',text,count=1)
args.output.write_text(text,encoding='utf-8')
