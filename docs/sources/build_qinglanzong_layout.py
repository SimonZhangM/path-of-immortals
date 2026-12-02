"""Rebuild the user's marked sect routes; numbered locations remain ordinary points."""
import json, re
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
plan = json.loads((ROOT/'docs/sources/qinglanzong-route-plan-annotated-20261120.json').read_text(encoding='utf-8'))
signs = json.loads((ROOT/'docs/sources/qinglanzong-signs-20261120.json').read_text(encoding='utf-8'))
parts = ['[gd_scene load_steps=1 format=3]\n\n']
resources = {'bg':('Texture2D','assets/map-quyu-qinglanzong.webp'), 'dot':('Texture2D','assets/map-dot.webp'), 'point':('Script','scripts/map/map_route_point.gd'), 'route':('Script','scripts/map/map_route.gd'), 'square':('Texture2D','assets/map-dot5.webp'), 'exit':('Texture2D','assets/map-icon-likai-zuo.webp')}
has_round_signs = bool(signs.get('rest_points')) or any(icon.get('frame') == 'round' for icon in signs['icons'].values())
if has_round_signs:
    resources.update({'rest_frame':('Texture2D','assets/map-dot3.webp'), 'outdoor_rest':('Texture2D','assets/map-icon-xiuxi-shiwai.webp')})
for key, icon in signs['icons'].items():
    resources[key] = ('Texture2D', icon['asset'])
for key,(kind,path) in resources.items():
    parts.append(f'[ext_resource type="{kind}" path="res://{path}" id="{key}"]\n\n')
for key,rect in [('square','37, 44, 288, 280'),('exit','15, 19, 270, 272')]:
    parts.append(f'[sub_resource type="AtlasTexture" id="Atlas_{key}"]\natlas = ExtResource("{key}")\nregion = Rect2({rect})\n\n')
if has_round_signs:
    for key,rect in [('rest_frame','28, 32, 316, 311'),('outdoor_rest','22, 10, 258, 283')]:
        parts.append(f'[sub_resource type="AtlasTexture" id="Atlas_{key}"]\natlas = ExtResource("{key}")\nregion = Rect2({rect})\n\n')
for key, icon in signs['icons'].items():
    rect = ', '.join(str(v) for v in icon['region'])
    parts.append(f'[sub_resource type="AtlasTexture" id="Atlas_{key}"]\natlas = ExtResource("{key}")\nregion = Rect2({rect})\n\n')
for index,r in enumerate(plan['routes'],1):
    num = r.get('number', index)
    values=[]
    pts=r['points']
    for i,p in enumerate(pts):
        before,after=pts[max(0,i-1)],pts[min(len(pts)-1,i+1)]
        tangent=[(after[k]-before[k])/8 for k in (0,1)]
        values += ([-v for v in tangent] if i else [0,0]) + (tangent if i<len(pts)-1 else [0,0]) + p
    packed=', '.join(f'{v:.4f}' for v in values)
    parts.append(f'[sub_resource type="Curve2D" id="Curve_{num}"]\nbake_interval = 4.0\n_data = {{\n"points": PackedVector2Array({packed})\n}}\npoint_count = {len(pts)}\n\n')
parts.append('[node name="QinglanzongLayout" type="Node2D"]\ntexture_filter = 4\n\n[node name="Background" type="Sprite2D" parent="."]\ntexture = ExtResource("bg")\ncentered = false\nmetadata/_edit_lock_ = true\n\n[node name="Routes" type="Node2D" parent="."]\n\n')
for index,r in enumerate(plan['routes'],1):
    num = r.get('number', index)
    a,b=r['from'],r['to']
    parts.append(f'[node name="R{num:02d}_N{a:02d}_N{b:02d}" type="Path2D" parent="Routes"]\ncurve = SubResource("Curve_{num}")\nscript = ExtResource("route")\nroute_id = "base.map.quyu.qinglanzong.route.r{num:02d}"\nstart_point = NodePath("../../Points/N{a:02d}")\nend_point = NodePath("../../Points/N{b:02d}")\n\n')
parts.append('[node name="Points" type="Node2D" parent="."]\n\n')
for n in plan['nodes']:
    i=n['number']; x,y=n['position']
    parts.append(f'[node name="N{i:02d}" type="Sprite2D" parent="Points"]\nposition = Vector2({x}, {y})\nscale = Vector2(0.224, 0.224)\ntexture = ExtResource("dot")\nscript = ExtResource("point")\npoint_id = "base.map.quyu.qinglanzong.point.n{i:02d}"\nlocation_note = "{n["name"]}"\n\n')
    if n['kind']=='exit':
        parts.append(f'[node name="Sign" type="Sprite2D" parent="Points/N{i:02d}"]\nposition = Vector2(0, -223.928571)\nscale = Vector2(0.95663265, 0.95663265)\ntexture = SubResource("Atlas_square")\n\n[node name="LocationIcon" type="Sprite2D" parent="Points/N{i:02d}/Sign"]\nscale = Vector2(0.820143885, 0.820143885)\ntexture = SubResource("Atlas_exit")\n\n')
    elif f'N{i:02d}' in signs.get('rest_points', []):
        parts.append(f'[node name="Sign" type="Sprite2D" parent="Points/N{i:02d}"]\nposition = Vector2(0, -223.928571)\nscale = Vector2(0.861276987, 0.861276987)\ntexture = SubResource("Atlas_rest_frame")\n\n[node name="RestIcon" type="Sprite2D" parent="Points/N{i:02d}/Sign"]\nscale = Vector2(0.688291799, 0.688291799)\ntexture = SubResource("Atlas_outdoor_rest")\n\n')
    elif f'N{i:02d}' in signs['points']:
        key = signs['points'][f'N{i:02d}']
        scale = signs['icons'][key]['scale']
        round_sign = signs['icons'][key].get('frame') == 'round'
        frame = 'rest_frame' if round_sign else 'square'
        frame_scale = '0.861276987' if round_sign else '0.95663265'
        icon_node = 'RestIcon' if round_sign else 'LocationIcon'
        parts.append(f'[node name="Sign" type="Sprite2D" parent="Points/N{i:02d}"]\nposition = Vector2(0, -223.928571)\nscale = Vector2({frame_scale}, {frame_scale})\ntexture = SubResource("Atlas_{frame}")\n\n[node name="{icon_node}" type="Sprite2D" parent="Points/N{i:02d}/Sign"]\nscale = Vector2({scale}, {scale})\ntexture = SubResource("Atlas_{key}")\n\n')
text=''.join(parts)
text=re.sub(r'load_steps=\d+',f'load_steps={text.count("[ext_resource ")+text.count("[sub_resource ")+1}',text,count=1)
(ROOT/'scenes/maps/qinglanzong_layout.tscn').write_text(text,encoding='utf-8')
