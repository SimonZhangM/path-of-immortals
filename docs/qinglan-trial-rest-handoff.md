# 青岚宗考核休息节点交接（2026-11-23）

**交接已完成（2026-11-23后续）：**本线程已按用户指定接入正式`rest_n32`，采用现有室外30%／1天／可选进食，满状态可执行休息；三图暂空。实际开始／取消／保存失败／成功目标切换已验证，服务专项38项与本交接专项34项全部通过。[当前配置及配图需求](qinglanzong-rest-shop-services.md)。下文“没有正式事件／等待另一线程”仅为此前交接记录，钩子与事务约定继续适用。

用户明确本线程处理节点、通路与任务目标，休息弹窗／恢复参数由另一线程负责。这里没有注册正式休息事件、配置恢复比例或耗时。

## 已完成的节点与任务衔接

- 地图：`base.map.quyu.qinglanzong`，采用用户更新的3339×2508底图；无损mipmap导入，源图不改。
- 蓝圈：`base.map.quyu.qinglanzong.point.n32`，名称“考核休息处”，原图坐标`(685, 2187)`，小屋门前。
- 红线：`base.map.quyu.qinglanzong.route.r34`，双向连接N31木傀与N32，依台阶弯曲。现30节点／32路线，其余节点与路线保持。
- 作者数据：`docs/sources/qinglanzong-route-plan-annotated-20261120.json`；用`docs/sources/build_qinglanzong_layout.py`重建，不直接改生成场景后丢失节点。
- 目标地点配置：`data/quests/qinglan_departure.json`的`trial_rest_location`。

木傀超时返回的同一次保存写入`trial_needs_rest=true`。提示对白结束后，当前目标／地图任务标记都指向N32，文本为“前往考核台后方的休息处，休息一次”。到达、打开弹窗、取消或休息失败不完成；在N32成功休息一次立即清除标记，目标重新指向N31。不要求恢复满状态或累计天数。之后再次超时，再要求新的一次休息；真实胜利清理未完成的休息引导。旧档无字段时默认false，不追溯伪造未记录的超时。

本轮仅改变任务引导，不额外禁止玩家手动回木傀挑战，也不强制检测是否更换阵盘。

## 下一线程接入约定

将正式`type: rest`事件绑定N32，建议稳定事件ID：`base.map_event.qinglanzong.rest_n32`；使用既有`MapTimeActions.rest()`流程。事件必须携带`point_id: base.map.quyu.qinglanzong.point.n32`，玩家实际`map_location`也必须在N32。

`MapTimeActions.rest()`已在成功候选、原子保存之前调用`QinglanDepartureQuest.record_rest(candidate, event)`。新事件使用原流程即可，无需再写任务状态或额外保存。保存失败则资源、日历和任务目标均不发布。若采用其他休息事务，仍应在同一次候选提交前调用此方法；不能在点击“开始”、弹窗打开或到达节点时调用。

界面需允许待休息考核任务实际完成一次休息，即使当前资源已满；可用`QinglanDepartureQuest.needs_trial_rest(loadout)`识别任务状态，并仅对N32处理。恢复幅度、耗时、食物与弹窗美术按用户给另一线程的要求配置，不从本测试参数推导正式规则。

## 验证

隔离测试`tests/qinglan_trial_rest_tests.gd -Render`35项0失败；其1%／1天只作测试fixture，未写入正式事件。覆盖新节点／曲线端点、真实寻路、目标与标记双向切换、实际休息事务部分恢复、保存失败回滚、旧档／读档、重复超时及胜利清理。既有木傀实际战斗测试`tests/shilianmukui_tests.gd`72项0失败，验证真实超时返回指向N32。

入口统一为`tests/run_t01.ps1 -Script res://tests/文件名.gd`；运行前隔离APPDATA／LOCALAPPDATA。截图与日志：`artifacts/qinglan-trial-rest-20261123`。未操作真实存档、未配置正式休息服务。休息服务由下一线程接好后，再验收完整点击休息流程。
