"""Build Qinglan mountain route geometry from the reviewed source coordinates."""
import json, re
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
plan = json.loads((ROOT / "docs/sources/qinglanshandao-route-plan-20261117.json").read_text(encoding="utf-8"))
old = (ROOT / "scenes/maps/diecuifeng_layout.tscn").read_text(encoding="utf-8")
ore_layout = (ROOT / "scenes/maps/xiyuanyaopo_layout.tscn").read_text(encoding="utf-8")
header = old[:old.index('[sub_resource type="Curve2D"')]
header = header.replace("map-quyu-diecuifeng.webp", "map-quyu-qinglanshandao.webp")
insert = '[ext_resource type="Texture2D" path="res://assets/map-icon-kuangshi.webp" id="ore"]\n\n'
header = header.replace('[sub_resource type="AtlasTexture" id="Atlas_hex"]', insert + '[sub_resource type="AtlasTexture" id="Atlas_hex"]')
header += '[sub_resource type="AtlasTexture" id="Atlas_ore"]\natlas = ExtResource("ore")\nregion = Rect2(19, 8, 258, 284)\n\n'
def node_block(text, number):
    match = re.search(r'\[node name="N%02d" type="Sprite2D" parent="Points"\].*?(?=\[node name="N\d+" type="Sprite2D" parent="Points"\]|\Z)' % number, text, re.S)
    return match.group(0)
signs = {k: node_block(old, n) for k,n in {"exit":1,"encounter":2,"chest":8,"rest":13,"herb":31}.items()}
signs["ore"] = node_block(ore_layout, 10)
for key, block in list(signs.items()):
    signs[key] = block[block.index('[node name="Sign"'):]
parts = [header]
for route in plan["routes"]:
    pts = route["points"]
    values = []
    for i, p in enumerate(pts):
        prev, after = pts[max(0,i-1)], pts[min(len(pts)-1,i+1)]
        tangent = [(after[a]-prev[a])/8 for a in (0,1)]
        incoming = [-v for v in tangent] if i else [0,0]
        outgoing = tangent if i < len(pts)-1 else [0,0]
        values += incoming + outgoing + p
    packed = ", ".join(f"{v:.4f}" for v in values)
    parts.append(f'[sub_resource type="Curve2D" id="Curve_{route["number"]}"]\nbake_interval = 4.0\n_data = {{\n"points": PackedVector2Array({packed})\n}}\npoint_count = {len(pts)}\n\n')
parts.append('[node name="QinglanshandaoLayout" type="Node2D"]\ntexture_filter = 4\n\n[node name="Background" type="Sprite2D" parent="."]\ntexture = ExtResource("bg")\ncentered = false\nmetadata/_edit_lock_ = true\n\n[node name="Routes" type="Node2D" parent="."]\n\n')
for r in plan["routes"]:
    parts.append(f'[node name="R{r["number"]:02d}_N{r["from"]:02d}_N{r["to"]:02d}" type="Path2D" parent="Routes"]\ncurve = SubResource("Curve_{r["number"]}")\nscript = ExtResource("route")\nroute_id = "base.map.quyu.qinglanshandao.route.r{r["number"]:02d}"\nstart_point = NodePath("../../Points/N{r["from"]:02d}")\nend_point = NodePath("../../Points/N{r["to"]:02d}")\n\n')
parts.append('[node name="Points" type="Node2D" parent="."]\n\n')
for n in plan["nodes"]:
    i=n["number"]
    x,y=n["position"]
    parts.append(f'[node name="N{i:02d}" type="Sprite2D" parent="Points"]\nposition = Vector2({x}, {y})\nscale = Vector2(0.224, 0.224)\ntexture = ExtResource("dot")\nscript = ExtResource("point")\npoint_id = "base.map.quyu.qinglanshandao.point.n{i:02d}"\nlocation_note = "{n["name"]}"\n\n')
    if n["kind"] in signs:
        parts.append(re.sub(r"Points/N\d+", f"Points/N{i:02d}", signs[n["kind"]]).rstrip()+"\n\n")
text = "".join(parts)
steps = text.count("[ext_resource ")+text.count("[sub_resource ")+1
text = re.sub(r"load_steps=\d+",f"load_steps={steps}",text,count=1)
(ROOT / "scenes/maps/qinglanshandao_layout.tscn").write_text(text, encoding="utf-8")
