# 装备与符箓强化配置

`enhancement_recipes.json`按稳定物品ID配置两阶段**累计属性值**，不是本次增加量。`stages[0]`为首次，`stages[1]`为二次；`attributes`使用基础物品字段路径，例如`base_damage`与`effects.0.value`。同一次伤害的两个表示须保持一致。

`attributes_confirmed`区分已确认属性；`material_id`、`material_count`、`fee`未确认时使用空ID／null，不用0代替未知。`confirmed`只在该阶段全部属性、材料与费用确认后设为true。现153件武器／防具／法器和28种符箓均有正式路线；避锋符暂不强化，暗器尚无强化配方。

普通装备主CD相对原始累计减0.5／1秒，原被动不增加CD，不改独立间隔。普通装备沿同品阶、同类别、同阶段辅装规则：首次消耗两件辅装，二次一件。具体数值、费用及材料以单件配方为准；`material_options`支持选择一种材料，不能混用凑数。材料交互与资格映射均已接入，不根据元素名或掉落来源猜测。

符箓配方使用`mode: consumable_batch`、`max_batch_size: 20`；每批1～20张同名同阶段随身未上阵符，数量保留，不消耗辅装。第一次粗灵玉1＋2灵石，第二次灵玉1＋2灵石，不足20张仍按整批收费。`material_options.stage`为本次输入阶段0或1。本体／入场CD、灵耗、共享使用间隔和持续名额不随强化改变。属性支持`effects.0.amount`及`effects.0.statuses.流血`等经过校验的路径。

运行链路：`EquipmentEnhancement`解析 → `MapEnhancementModel`预览 → `MapEnhancementTransaction`原子结算 → Registry与Simulation读取实际阶段 → UI显示。事务先在候选状态检查与落盘，成功才发布；失败不扣物品／材料／灵石。实际强化状态属于单个`unit_id`，不同阶段分叠，不修改共享物品定义。铁匠铺负责武防，宗门商铺负责法器与符箓；未定配方禁用。

普通装备生成器`tools/build_enhancement_recipes.py`保留已有符箓批量配方；符箓与暗器增补由`tools/build_consumable_integration_20261202.py`维护。详细规则与价格见[本轮正式接入](../../docs/consumable-integration-20261202.md)，原强化与商铺规则见[强化专题](../../docs/equipment-star-enhancement-design.md)。
