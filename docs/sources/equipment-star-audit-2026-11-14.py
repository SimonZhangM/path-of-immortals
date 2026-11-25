"""Historical FIRST-DRAFT audit, superseded by the two-enhancement design.

Run: python -X utf8 docs/sources/equipment-star-audit-2026-11-14.py
Writes documentation evidence beside this script; never runs Godot or edits data.
Proposed three-stage fees and resale factor are obsolete scenarios, not current
game rules. Do not use this script to calculate the new monthly-stock design.
"""
import hashlib
import json
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
INPUTS = {}


def read(path):
    raw = (ROOT / path).read_bytes()
    INPUTS[path] = hashlib.sha256(raw).hexdigest()
    return json.loads(raw.decode("utf-8-sig"))


items = read("data/maps/inventory_items.json")
prices = read("data/shops/item_base_prices.json")["prices"]
rules = read("data/shops/trade_rules.json")["pricing"]
shops = defaultdict(list)
for p in sorted((ROOT / "data/shops").glob("qingshizhen_*.json")):
    shop = read(p.relative_to(ROOT).as_posix())
    for row in shop.get("products", []):
        shops[row["item_id"]].append(shop["title"])

artifact_groups = {
    "恢复": ["warm_jade", "t01_0019", "t01_0020", "t01_0021", "t01_0083", "t01_0084", "t01_0085", "t01_0086", "t01_0088"],
    "攻击": ["t01_0087", "t01_0089", "t01_0090", "t01_0093", "t01_0099"],
    "防护": ["t01_0091", "t01_0094", "t01_0095", "t01_0096", "t01_0100"],
    "功能": ["t01_0092", "t01_0097", "t01_0098", "training_guide_stone"],
}
artifact_lookup = {"base.map_item." + i: group for group, ids in artifact_groups.items() for i in ids}


def buy(item_id):
    if item_id not in prices:
        return None
    return (prices[item_id] * rules["buy_factor_bps"] + 9999) // 10000


def sell(item_id, factor=None):
    if item_id not in prices:
        return None
    return prices[item_id] * (rules["sell_factor_bps"] if factor is None else factor) // 10000


equipment = []
for item in items:
    category = item.get("category")
    if category not in ("weapon", "armor", "artifact"):
        continue
    group = item.get("damage_type") if category == "weapon" else item.get("subcategory") if category == "armor" else artifact_lookup[item["id"]]
    equipment.append({
        "id": item["id"], "name": item["name"], "quality": item["quality"], "category": category,
        "proposed_match_group": group,
        "base_price": prices.get(item["id"]), "current_buy_quote": buy(item["id"]),
        "current_sell_quote": sell(item["id"]), "stocked_at": shops[item["id"]],
        "quest_item": item.get("quest_item", False), "quest_until_realm": item.get("quest_until_realm"),
        "acquisition_flag": item.get("acquisition_flag", ""),
        "cooldown": item["cooldown"], "base_stamina_cost": item.get("base_stamina_cost", 0),
        "spirit_cost": item.get("spirit_cost", 0), "armor_capacity": item.get("armor_capacity", 0),
        "armor_type": item.get("armor_type", ""), "effects": item.get("effects", []),
        "link_reward": item.get("link_reward", {}),
    })

materials = read("data/maps/minerals.json") + read("data/maps/enemy_materials.json")
enemies = [read(p.relative_to(ROOT).as_posix()) for p in sorted((ROOT / "data/enemies").glob("*.json"))]
equipment_ids = {r["id"] for r in equipment}
equipment_loot = [(e["id"], r["item_id"]) for e in enemies for r in e.get("loot", []) if r["item_id"] in equipment_ids]
chests = [read(p.relative_to(ROOT).as_posix()) for p in sorted((ROOT / "data/map_events").glob("*chest*.json"))]
chest_rules = read("data/maps/chest_pools.json")

# Candidate fee schedule, shared only by the three lower-quality examples.
fee = [2, 4, 8]
material_count = [1, 2, 3]
recipe_multipliers = [3, 3, 2]
units, cumulative_fee, cumulative_materials = 1, 0, 0
steps = []
for star, multiplier in enumerate(recipe_multipliers, 1):
    units *= multiplier
    cumulative_fee = cumulative_fee * multiplier + fee[star - 1]
    cumulative_materials = cumulative_materials * multiplier + material_count[star - 1]
    steps.append({"star": star, "equipment_units": units, "cumulative_fee": cumulative_fee, "cumulative_materials": cumulative_materials})

samples = [
    ("猎弓（匕首辅材）", "hunting_bow", "t01_0005", "t01_0039", "base.material.cutiekuang", [[14], [19], [24], [27]]),
    ("猎弓（猎弓辅材）", "hunting_bow", "hunting_bow", "t01_0039", "base.material.cutiekuang", [[14], [19], [24], [27]]),
    ("匕首", "t01_0005", "t01_0005", "t01_0040", "base.material.cutiekuang", [[4], [6], [8], [9]]),
    ("粗布甲", "coarse_cloth_armor", "coarse_cloth_armor", "t01_0055", "base.material.shanlang_hide", [[7, 4], [10, 6], [13, 7], [15, 8]]),
    ("养息珠", "t01_0020", "t01_0020", "t01_0084", "base.material.xilutai", [[12], [15], [18], [20]]),
]
calculations = []
for name, main, auxiliary, target, material, stats in samples:
    main, auxiliary, target = ["base.map_item." + i for i in (main, auxiliary, target)]
    scenarios = []
    for factor in (5000, 2000):
        s = sell(auxiliary, factor)
        main_sell = sell(main, factor)
        alternative = buy(target) - main_sell
        costs = []
        for step in steps:
            opp = (step["equipment_units"] - 1) * s
            costs.append({
                "star": step["star"], "auxiliary_opportunity_cost": opp,
                "with_owned_materials": opp + step["cumulative_fee"] + step["cumulative_materials"] * sell(material),
                "with_purchased_materials_quote": opp + step["cumulative_fee"] + step["cumulative_materials"] * buy(material),
            })
        missing = [{"missing_auxiliaries": k,
                    "with_owned_materials": costs[1]["with_owned_materials"] + k * (buy(auxiliary) - s),
                    "with_purchased_materials_quote": costs[1]["with_purchased_materials_quote"] + k * (buy(auxiliary) - s)} for k in range(9)]
        scenarios.append({"equipment_sell_factor_bps": factor, "main_sell": main_sell, "auxiliary_sell": s,
                          "replacement_net_quote": alternative, "costs": costs,
                          "two_star_saving_owned_materials": alternative - costs[1]["with_owned_materials"],
                          "missing_auxiliaries": missing})
    calculations.append({"name": name, "main": main, "auxiliary": auxiliary, "benchmark": target, "benchmark_stock": shops[target],
                         "main_buy": buy(main), "auxiliary_buy": buy(auxiliary), "material": material, "material_buy": buy(material),
                         "material_sell": sell(material), "material_stock": shops[material],
                         "proposed_stats_zero_to_three": stats, "scenarios": scenarios})

assert len(equipment) == 95 and len(artifact_lookup) == 23
assert {r["id"] for r in equipment if r["category"] == "artifact"} == set(artifact_lookup)
assert all(r.get("enhancement_level", 0) == 0 for r in items if r["id"] in equipment_ids)
assert steps == [
    {"star": 1, "equipment_units": 3, "cumulative_fee": 2, "cumulative_materials": 1},
    {"star": 2, "equipment_units": 9, "cumulative_fee": 10, "cumulative_materials": 5},
    {"star": 3, "equipment_units": 18, "cumulative_fee": 28, "cumulative_materials": 13},
]
assert not equipment_loot
result = {
    "as_of": "2026-11-14", "status": "Historical first-draft snapshot. Three-stage enhancement and the proposed 20% resale factor are superseded; NOT current rules or combat validation.",
    "source_sha256": INPUTS, "current_trade_rules": rules,
    "equipment_count": len(equipment), "counts": dict(Counter(r["category"] + "/" + r["quality"] for r in equipment)),
    "artifact_proposed_group_counts": dict(Counter(artifact_lookup.values())),
    "equipment": equipment, "materials_without_base_price": [x["id"] for x in materials if x["id"] not in prices],
    "nonzero_catalog_enhancement_levels": [],
    "enemy_equipment_loot": equipment_loot, "chest_rules": chest_rules,
    "chest_quality_counts": dict(Counter(c["quality"] for c in chests)),
    "candidate_cumulative_recipe": steps, "sample_calculations": calculations,
}
target = HERE / "equipment-star-audit-2026-11-14.json"
target.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

lines = ["# 强化候选覆盖清单｜2026-11-14", "", "来源：运行目录与实际价格表。分类为本次建议，未接入游戏；价格是现行公式报价，非货架保证。任务保护物即使有基价也不表示可出售或作为辅材。", "", "[方案正文](../equipment-star-enhancement-design.md) · [可复算脚本](equipment-star-audit-2026-11-14.py) · [完整数据及算式](equipment-star-audit-2026-11-14.json)", "", "共95件：武器36、防具36、法器23。星级表尚未逐件定稿；此清单只保证不漏条目，不表示95件均已平衡。", "", "| ID（省略base.map_item.） | 名称 | 品阶 | 类型／建议强化组 | 现买／卖价 | 当前现货 | 例外 |", "|---|---|---|---|---:|---|---|"]
for row in equipment:
    tags = []
    if row["quest_item"]:
        tags.append("任务保护；主材／辅材资格须单独处理")
    if row["acquisition_flag"]:
        tags.append("获取有剧情门槛")
    if row["base_price"] is None:
        tags.append("缺基价")
    quote = "未定" if row["base_price"] is None else f'{row["current_buy_quote"]}／{row["current_sell_quote"]}'
    lines.append(f'| {row["id"].removeprefix("base.map_item.")} | {row["name"]} | {row["quality"]} | {row["category"]}／{row["proposed_match_group"]} | {quote} | {"、".join(row["stocked_at"]) or "无"} | {"；".join(tags) or "—"} |')
(HERE / "equipment-star-coverage-2026-11-14.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
print(json.dumps({"equipment": len(equipment), "artifact_groups": result["artifact_proposed_group_counts"],
                  "missing_material_prices": len(result["materials_without_base_price"]),
                  "chests": result["chest_quality_counts"],
                  "sample_current_vs_proposed_savings": {c["name"]: [s["two_star_saving_owned_materials"] for s in c["scenarios"]] for c in calculations}}, ensure_ascii=False))
