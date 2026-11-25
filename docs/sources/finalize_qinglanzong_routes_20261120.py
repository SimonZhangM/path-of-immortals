"""Record the adopted marked routes and the verified mid-route main-quest trigger."""
from pathlib import Path
import json,hashlib,re
ROOT=Path(__file__).resolve().parents[2]
plan=json.loads((ROOT/'docs/sources/qinglanzong-route-plan-annotated-20261120.json').read_text(encoding='utf-8'))
refs=ROOT/'docs/sources/qinglanzong-routes-20261120'
reference=json.loads((refs/'shop18-registration.json').read_text(encoding='utf-8'))
assert hashlib.sha256((ROOT/'assets/map-qinglanzong.png').read_bytes()).hexdigest()==reference['map_sha256']
results={}
for test,pattern in [('qinglanzong_tests',r'QINGLANZONG: (\d+) checks, (\d+) failures'),('qinglan_reunion_tests',r'QINGLAN_REUNION_ROUTE (\{.*\})'),('qinglan_road_dialogue_tests',r'QINGLAN_ROAD (\{.*\})'),('qinglan_gate_tests',r'QINGLAN_GATE (\{.*\})'),('map_travel_tests',r'MAP TRAVEL RESULT: (\d+) checks, (\d+) failures')]:
    text=(ROOT/f'artifacts/{test}.stdout.log').read_text(encoding='utf-8')
    match=re.search(pattern,text);assert match,test
    result=json.loads(match[1]) if match[1].startswith('{') else {'checks':int(match[1]),'failures':int(match[2])}
    assert result['failures']==0
    results[test]=result
results['total_checks']=sum(r['checks'] for r in results.values())
results['source_map_unchanged']=True
results['node_count']=len(plan['nodes']);results['route_count']=len(plan['routes'])
results['rendered']=['artifacts/qinglanzong-routes-20261120/route-overview.png','artifacts/qinglanzong-routes-20261120/map-1920.png','artifacts/qinglanzong-routes-20261120/map-2560.png','artifacts/qinglan-reunion-route-20261120/reunion-blue-point.png','artifacts/qinglan-reunion-route-20261120/reunion-resumed.png']
(ROOT/'artifacts/qinglanzong-routes-20261120/validation.json').write_text(json.dumps(results,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
def prepend(path,entry):
    p=ROOT/path;s=p.read_text(encoding='utf-8')
    if entry.strip() in s:return
    first,rest=s.split('\n',1)
    p.write_text(first+'\n\n'+entry.strip()+'\n'+rest,encoding='utf-8')
table='\n'.join(f'| {n["annotation"]} | N{n["number"]:02d} | {n["name"] or "暂不定（普通通行点）"} | {n["position"][0]}, {n["position"][1]} |' for n in sorted([n for n in plan['nodes'] if n['annotation'].isdigit()],key=lambda n:int(n['annotation'])))
entry='''## 用户标注路线与4-7途中重逢（2026-11-20最新）

已按用户全图红线、商铺蓝点补图和重逢蓝点补图实施，**27节点／28段曲线**，覆盖下方16点临时主路记录。左下角N01（400,2425）继续作为青岚山道N22的双向转场；其余26点均普通节点。6号保留无名称的通行点，不注册功能；18号宗门商铺仅登记地点，不开启交易。5号遵从本次用户原文“刘云峰”，历史建议“流云峰”不自动覆盖。

[实际路线全图](../artifacts/qinglanzong-routes-20261120/route-overview.png) · [可编辑坐标与连接源](sources/qinglanzong-route-plan-annotated-20261120.json) · [标注原图](sources/qinglanzong-routes-20261120/user-routes.jpg) · [18号蓝点](sources/qinglanzong-routes-20261120/user-shop18.png)。重建仍使用sources/build_qinglanzong_layout.py，现读取新标注源；原临时主路JSON保留作历史。

### 编号地点对应

图上编号是用户场景编号，与稳定节点ID分开。N01～N16均保留可解析，旧临时主路点按标注移动、部分转为相邻场景点；既有存档仍能恢复节点ID，但落脚和探索按新版位置解释。新增支路用N17～N27，所有节点与曲线由同一布局驱动。

| 图上编号 | 游戏节点 | 场景名称 | 原图坐标 |
| --- | --- | --- | --- |
'''+table+'''

9个对勾对应：N01转场，N04廊外岔口、N06古木庭院、N08院后岔口、N09灵栖峰岔口、N11临瀑桥头、N12长阶桥头、N14殿前岔口、N15殿前广场。除N01外均无额外服务路牌。世界探索总数自动读取为27点。

### 4-7在行进途中触发

主线4-6山门通报已完成后，沿N01↔N03（图示14弟子居所）的R01行进，在原图约**(670.21,2304.30)**触发既有沈砚舟重逢12句对白。蓝点没有新增图节点、路牌或NPC停靠点；入山时原转场确认保持。已在宗内的旧档也可从反向经过同一蓝点触发，已完成者不重播。

[蓝点原图与映射](sources/qinglanzong-routes-20261120/user-reunion-route.png) · [投影记录](sources/qinglanzong-routes-20261120/reunion-registration.json) · [途中检查点设计](qinglanzong-route-reunion-20261120.md)。原图蓝点模板匹配约(671.33,2308.63)，投到当前道路曲线约4.48px；配置弧长比例0.41366863，实际Godot烘焙点与记录误差小于2px。18号图2蓝点映射为(1932,1968)，位于N04→货栈N17途中，单独分段为宗门商铺N05。

MapTravelState按当前路段弧长精确推进到检查点再发事件，支持大步长与反向，不使用每帧碰撞半径。剧情保存route_resume、对白行号和原目的地，存盘失败不发布完成状态、可重试；读档继续在蓝点，结束后继续原路。到达节点才继续既有地图位置存档规则，未增加全局自由坐标存档。任务指引目标为N03，以便进入这段路线；不会在N03才触发或新开考核目标。

### 本次验证

隔离APPDATA、LOCALAPPDATA与存档。tests/qinglanzong_tests.gd -Render：172项；tests/qinglan_reunion_tests.gd -Render：68项；直接受影响的map_travel_tests：44项、qinglan_road_dialogue_tests：64项、qinglan_gate_tests：36项，合计**384项、0失败**。[核验记录](../artifacts/qinglanzong-routes-20261120/validation.json)。首轮修正新增脚本缩进和测试变量类型后，最终上述检查全部通过。

已目视全图曲线、[1080p运行图](../artifacts/qinglanzong-routes-20261120/map-1920.png)、[途中对白](../artifacts/qinglan-reunion-route-20261120/reunion-blue-point.png)及[读档续播](../artifacts/qinglan-reunion-route-20261120/reunion-resumed.png)，1080p／2K边界检查通过；地图原图SHA256不变。仅既有Windows根证书回退提示。未跑无关全量回归或鼠标专项，未改真实存档，无提交推送。宗门服务、6号场景、4-8起考核仍待后续指定。
'''
prepend('docs/qinglanzong-map-integration.md',entry)
prepend('PROJECT_PROGRESS.md','''## 青岚宗标注路线与4-7途中重逢接入（2026-11-20）

按用户三张标注图完成27节点／28路线：左下N01↔山道N22转场，其余26普通点；18宗门商铺位于补图蓝点，6号保留无名称通行点，5号按用户原文“刘云峰”。N01～N16保留，图上场景编号与稳定ID分开。[节点表、路线全图及验证](docs/qinglanzong-map-integration.md#用户标注路线与4-7途中重逢2026-11-20最新)。

主线4-7在N01→图示14弟子居所N03的途中蓝点（约670.21,2304.30）触发，不新增节点。当前路段弧长检查点精确截停移动；既有12句对白逐句保存，读档恢复同一途中位置与目的地，结束继续行走、已完成不重播、失败允许重试。沿用4-6前置，反向经过也可补触发；任务导航指向该路段终点，不自动接考核或宗门交易。[设计与持久化范围](docs/qinglanzong-route-reunion-20261120.md)。

已做：隔离地图／路线172项、途中重逢68项，直接关联移动44项／4-5对白64项／4-6门岗36项，合计384项0失败；全图曲线、1080p游戏与对白／读档画面目视、1080p／2K铺满检查、源底图哈希与定向diff检查。首轮新增缩进／测试类型问题已修正；最终仅既有证书回退提示。未做无关全量或鼠标检查，未改真实存档、原图或季节资源，无提交推送。下一步为用户指定宗门功能、6号名称或4-8后续，覆盖此前4-7未绑定与16点临时路线状态。''')
prepend('00_新线程必读_当前进度与下一步.md','''**青岚宗路线／4-7已接（2026-11-20最新）：**[27点28线、编号地点表与实际画面](docs/qinglanzong-map-integration.md#用户标注路线与4-7途中重逢2026-11-20最新)。左下N01↔山道N22；18商铺为普通点，6号暂不定。4-7在入口到14弟子居所途中蓝点触发，无新增节点，逐句存档、原路段恢复和完成不重播已验证；5套直接相关检查384项通过。覆盖下方16点／4-7待绑定记录；宗门服务和4-8起仍未接。''')
prepend('docs/02_专题路线图_后续设计任务.md','''**宗门路线与4-7完成（2026-11-20）：**[27点28线＋蓝点途中重逢](qinglanzong-map-integration.md#用户标注路线与4-7途中重逢2026-11-20最新)已接并完成384项直接验证。6号不定名、18商铺普通点，4-8起和建筑服务按用户后续安排；覆盖下方4-7待绑定。''')
prepend('docs/03_文档导航_按任务查阅.md','''青岚宗用户标注路线与途中重逢（2026-11-20）：[运行节点表／曲线／384项验证](qinglanzong-map-integration.md#用户标注路线与4-7途中重逢2026-11-20最新) · [路线源](sources/qinglanzong-route-plan-annotated-20261120.json) · [弧长检查点与对白恢复设计](qinglanzong-route-reunion-20261120.md)。27点28线，左下出口保持，4-7蓝点不增加节点。''')
prepend('docs/map-editing-guide.md','''**青岚宗标注路线（2026-11-20）：**27点28线，编辑qinglanzong_layout.tscn；[编号地点与源JSON](qinglanzong-map-integration.md#用户标注路线与4-7途中重逢2026-11-20最新)。N01山道出口，图示14=N03；4-7位于R01弧长0.41366863处的途中检查点，无额外节点。修改入口曲线后应重新核对蓝点弧长；旧N01～N16保持可解析。''')
prepend('docs/序章任务/05_实施衔接与待办.md','''## 主线4-7蓝点途中触发（2026-11-20最新）

用户指定青岚宗左下转场点到图示14弟子居所之间、补图蓝点触发，现已接入N01↔N03的R01弧长0.41366863处，原图约(670.21,2304.30)。无新增图节点；须完成4-6，正反经过均可首次触发，已完成不重播。沿用12句重逢对白、沈砚舟头像、实际修为／称呼及私密信息边界。

新增途中检查点和对白route_resume存档，逐句保存、读档同位置续播、失败重试、结束继续原目的地；任务导航指向N03让玩家经过此路段。68项专项及地图172／移动44／4-5 64／4-6 36项共384项通过，隔离存档与画面已核对。[完整接入／坐标／画面](../qinglanzong-map-integration.md#用户标注路线与4-7途中重逢2026-11-20最新)。覆盖下方“4-7未绑定”记录；4-8起考核和宗门服务尚未实施。''')
prepend('README.md','''**青岚宗标注路线与途中重逢（2026-11-20）：**重启后使用27点28线，左下出口保持对接青岚山道；18宗门商铺仅普通地点，6号暂不定。完成山门通报后，从入口走向14弟子居所，会在用户蓝点途中触发4-7沈砚舟对白，支持读档续播与结束继续前行。[编号地点、画面与384项验证](docs/qinglanzong-map-integration.md#用户标注路线与4-7途中重逢2026-11-20最新)。''')
print('Updated route/story progress and navigation; source image unchanged; 384 direct checks recorded.')
