# 装备强化预览配置

`enhancement_recipes.json`按稳定物品ID配置两阶段**累计属性值**，不是本次增加量。`stages[0]`为首次，`stages[1]`为二次；`attributes`使用基础物品字段路径，例如`base_damage`与`effects.0.value`。同一次伤害的两个表示须保持一致。

`attributes_confirmed`区分已确认属性；`material_id`、`material_count`、`fee`未确认时使用空ID／null，不用0代替未知。`confirmed`只在该阶段全部属性、材料与费用确认后设为true。当前三件下品穿刺武器和粗布甲主属性已确认，其余91件未配置时UI显示实际基础值及“待确认”。

共用CD累计减幅为0／0.2／0.5秒。`costs_by_quality`提供两阶段费用；单件null回退到共用档位。基础材料下品2份、凡品4份，两阶段相同；配方明确`material_kind:"special"`时读`special_material_count`（1份），省略类型默认为basic，未知类型无有效用量。特殊资格须由具体材料适配映射确定，不能根据元素名或掉落来源猜测。未知高品档位不当0；未分配material_id仍不能执行。材料选择交互与资格映射尚未接入。

目前由`MapEnhancementModel`用于只读预览。尚未提供强化事务、单件强化持久化或战斗属性解析，不可把此表或`confirmed`视作已经开放扣费执行。正式实现时需统一校验属性路径、同步效果字段、按unit_id保存、原子扣除具体辅材／材料／手工费；不得修改共享物品定义以免同名全部升级。
