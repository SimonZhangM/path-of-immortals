# 选择丹方至炼丹结果：全流程验证（2026-12-02）

本轮按用户要求测试真实青石镇地图中的炼丹房，使用实际控件点击选择丹方、翻页、确认、批次加减、炼制、再次炼制；不只调用结算函数。新增脚本为[alchemy_flow_20261202_tests.gd](../tests/alchemy_flow_20261202_tests.gd)。正式配方及成功率保持，使用隔离夹具的生产流水种子覆盖成功与失败，并非成功率统计实验。

## 最终结果

| 轮次 | 丹方 | 炉数 | 结果 | 实际获得 | 炉资 | 游戏日 |
| --- | --- | ---: | --- | ---: | ---: | ---: |
| 1 | 止血丹方 | 1 | 成功 | 止血丹3 | 1 | 1 |
| 2 | 止血丹方 | 1 | 失败 | 0 | 1 | 1 |
| 3 | 止血丹方 | 5 | 4成1败 | 止血丹12 | 5 | 5 |
| 4 | 金髓丹方 | 2 | 成功 | 金髓丹4 | 6 | 4 |
| 5 | 止血丹方 | 2 | 成功 | 止血丹6 | 2 | 2 |

共5轮11炉，产出25份（21止血丹、4金髓丹），消费15灵石、13游戏日。每轮核对材料逐项扣除、产出入袋、丹方不消耗、生产流水仅提交一次、存档重载的物品／灵石／日期／成就一致；再次炼制保留丹方与批次且不额外扣费。

界面流程210项、结算边界145项，共355项断言0失败。覆盖无丹方空态／取消、22张随身丹方翻页、过滤选方、确认回填、两材料只占左右槽／三材料占左中右、批次按钮、成功失败页面、再次炼制、材料不足／灵石不足禁用且点击无副作用，以及后端的满袋、存档写入失败原子性、境界资格与非法批次数。

界面按1080p及2K执行，已目视选方、两味／三味准备、成功、失败、再次炼制及材料不足、筛选空槽，未见关键内容缺失或相互遮挡；长功效沿滚动区域显示。确认数量与背包一致。全部画面来自实际地图，非拼接效果图。

## 证据与边界

- [每轮结果](../artifacts/alchemy-flow-20261202/rounds.json) · [完整流程日志](../artifacts/alchemy-flow-20261202/flow.log) · [结算边界日志](../artifacts/alchemy-boundary-20261202/production.log)。
- [选方](../artifacts/alchemy-flow-20261202/recipe-picker.png) · [准备](../artifacts/alchemy-flow-20261202/preparation.png) · [三味材料／2K](../artifacts/alchemy-flow-20261202/preparation-three-materials-1440.png)。
- [成功](../artifacts/alchemy-flow-20261202/success.png) · [失败](../artifacts/alchemy-flow-20261202/failure.png) · [再次炼制](../artifacts/alchemy-flow-20261202/again-preparation.png)。
- [灵石不足](../artifacts/alchemy-flow-20261202/insufficient-money.png) · [材料不足](../artifacts/alchemy-flow-20261202/insufficient-materials.png) · [筛选后空槽](../artifacts/alchemy-flow-20261202/filtered-picker-1440.png)。

结算边界runner返回0。实际地图流程断言全过，但Godot退出仍报告299个资源未释放及相关渲染资源告警，runner因此非零；这是已有UI测试退出问题，本轮未修，不将本次报告为整个进程干净通过。系统根证书fallback仍在。

初次夹具装入22方及全材料时使用40种容量，导致成功产物被满袋保护拒绝；已将隔离夹具设为正式100种容量。第二轮夹具为覆盖分支重设流水时重复使用旧流水，触发生产ID冲突；已修为严格递增。两项均为测试准备问题，未修改运行生产规则。

APPDATA及LOCALAPPDATA隔离到项目artifacts；地图启动用空存档路径，之后只写本报告目录working.json。未读写用户真实存档、未给真实角色赠物。未运行无关战斗或全量回归，未改生产数值或UI，无提交推送。

## 复现

流程：将APPDATA／LOCALAPPDATA指向项目`artifacts/alchemy-flow-20261202/appdata-flow`和`localappdata-flow`，执行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/alchemy_flow_20261202_tests.gd -Render`。

边界：将相同环境变量指向`artifacts/alchemy-boundary-20261202/`下隔离目录，执行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/alchemy_production_tests.gd`。既有边界脚本的数据文件仍保存在其原artifacts/alchemy-integration-20261201/下。
