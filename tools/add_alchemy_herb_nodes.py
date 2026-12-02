"""Two approved herb branches; preserves existing routes and harvest nodes."""
import json
import re
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]

def main():
    for area,node,origin,route,xy,title,item,prose,art in [
        ('qinglanshandao',36,12,36,(996,1038),'金纹石隙','jinwenjue','石壁脚下生着几丛青灰蕨叶，暗金叶脉在山光中隐现。','jinwenshixi'),
        ('diecuifeng',35,13,37,(1395,423),'背阴苓坡','houtuling','背阴岩土间伏着灰黄菌核，粗朴表皮留有层叠土纹。','beiyinlingpo'),
    ]:
        path=ROOT/f'scenes/maps/{area}_layout.tscn';s=path.read_text(encoding='utf-8')
        if f'[node name="N{node}" ' not in s:
            x,y=map(float,re.search(rf'\[node name="N{origin:02}"[^\n]+\nposition = Vector2\(([^,]+), ([^)]+)\)',s).groups())
            curve=f'''[sub_resource type="Curve2D" id="Curve_{route}"]
bake_interval = 4.0
_data = {{
"points": PackedVector2Array(0, 0, 0, 0, {x}, {y}, 0, 0, 0, 0, {xy[0]}, {xy[1]})
}}
point_count = 2

'''
            i=s.index('[node name=');s=s[:i]+curve+s[i:]
            steps=re.search(r'load_steps=(\d+)',s);s=s[:steps.start(1)]+str(int(steps[1])+1)+s[steps.end(1):]
            i=s.index('[node name="Points"')
            s=s[:i]+f'''[node name="R{route}_N{origin:02}_N{node}" type="Path2D" parent="Routes"]
curve = SubResource("Curve_{route}")
script = ExtResource("route")
route_id = "base.map.quyu.{area}.route.r{route}"
start_point = NodePath("../../Points/N{origin:02}")
end_point = NodePath("../../Points/N{node}")

'''+s[i:]
            s+=f'''
[node name="N{node}" type="Sprite2D" parent="Points"]
position = Vector2({xy[0]}, {xy[1]})
scale = Vector2(0.224, 0.224)
texture = ExtResource("dot")
script = ExtResource("point")
point_id = "base.map.quyu.{area}.point.n{node}"
location_note = "{title}"

[node name="Sign" type="Sprite2D" parent="Points/N{node}"]
position = Vector2(0, -223.928571)
scale = Vector2(0.81168831, 0.81168831)
texture = SubResource("Atlas_hex")

[node name="EventIcon" type="Sprite2D" parent="Points/N{node}/Sign"]
scale = Vector2(0.714051873, 0.714051873)
texture = SubResource("Atlas_plant")
'''
            path.write_text(s,encoding='utf-8')
        event=dict(id=f'base.map_event.{area}.gathering_n{node}',type='gathering',point_id=f'base.map.quyu.{area}.point.n{node}',
                   trigger='arrival',title=title,item_id=f'base.material.{item}',reward_prefix=f'base.map_reward.{area}.gathering_n{node}',
                   presentation=dict(description=prose,illustration=f'res://assets/tanchuang-caiyao-{area}-{art}.webp'))
        f=f'data/map_events/{area}_gathering_n{node}.json'
        (ROOT/f).write_text(json.dumps(event,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
        p=ROOT/f'data/maps/{area}.json';d=json.loads(p.read_text(encoding='utf-8'))
        assert isinstance(d['event_files'],list)
        if 'res://'+f not in d['event_files']:d['event_files'].append('res://'+f)
        p.write_text(json.dumps(d,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

if __name__=='__main__':main()
