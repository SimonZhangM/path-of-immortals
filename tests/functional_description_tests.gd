extends SceneTree
var checks := 0
var failures := 0
const OUT := "res://artifacts/functional-descriptions-20261118/"
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(label)
func run() -> void:
	create_timer(50).timeout.connect(func(): quit(2))
	var registry := ContentRegistry.new()
	check(registry.load_base_content(), "production registry")
	var loaded := MapLoadoutStore.create_state(registry, registry.get_board("base.board.bag"))
	check(loaded.error.is_empty(), "catalog")
	if not loaded.error.is_empty(): quit(1); return
	registry = loaded.state.registry
	var claw := registry.get_item("base.organ.shanlang_claw")
	check(claw != null and not registry._items.values().any(func(item: ItemData): return item.id.begins_with("base.weapon.") and item.icon_path == claw.icon_path), "wolf claw has no prototype weapon alias")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ItemTooltip.FUNCTIONAL_DESCRIPTIONS_PATH)).items
	check(catalog.size() == 273, "273 definitions")
	DirAccess.make_dir_recursive_absolute(OUT)
	# The generator already checks the complete published text. For a UI change
	# use one real item per category and stage. Recheck every item on data changes.
	var full := OS.get_environment("POI_CATALOG_FULL") == "1"
	var covered := {}
	var versions := 0
	var verified := 0
	var longest_id := ""
	var longest_size := 0
	for id: String in catalog:
		var base := registry.get_item(id)
		check(base != null, "published definition exists " + id)
		for stage: String in catalog[id]:
			versions += 1
			var approved: String = catalog[id][stage]
			if int(stage) == 0 and approved.length() > longest_size:
				longest_id = id
				longest_size = approved.length()
			if base == null: continue
			var key := str(base.category)+":"+stage
			if not full and covered.has(key): continue
			covered[key]=true
			verified += 1
			var text := ItemTooltip.effect_text(EquipmentEnhancement.item(base,int(stage)))
			check(text == approved, "runtime description "+id+" stage "+stage)
			if base.category == "armor" and id.begins_with("base.map_item."):
				var resource := "护甲" if base.armor_capacity > 0 else "灵盾"
				check(text.begins_with("防护：" + resource + "上限增加") and not text.contains("\n上限：") and not text.contains("上阵防护："), "merged protection " + id)
				var has_set := not str(base.combat.get("lineage", "")).is_empty()
				var grants_bonus := has_set and base.armor_slot == "身甲"
				check(text.contains("\n套装：") == has_set and text.contains("\n联动：") == grants_bonus, "armor set " + id)
				if has_set:
					check(text.contains("。套件需与身甲相邻。") and text.get_slice("套装：", 1).get_slice("。", 0).contains("＋"), "set adjacency " + id)
				if grants_bonus:
					check(text.contains("且身甲每次触发额外回复"), "only body armor grants the bonus " + id)
				check(not text.contains("受击增益") and not text.contains("独立计时"), "plain armor cooldown " + id)
				if base.combat.get("lineage") == "base.lineage.travel":
					check(ItemTooltip._colored(text, ItemTooltip.highlighted_keywords()).contains("皮护甲＋") and ItemTooltip.keyword_meanings(base)["套装"].contains("重复部位只算一件"), "leather set names and placement")
				if base.combat.get("equipment_rules", {}).get("op") == "opening_armor":
					check(text.split("\n")[1] == "上阵：开战时，直接提供%d点护甲。" % [16,18,21][int(stage)] and ItemTooltip.keyword_meanings(base)["上阵"].contains("每面盾"), "opening shield per instance")
			if text.contains("冷却："): check(text.split("\n")[-1].begins_with("冷却："), "cooldown last "+id)
			if text.contains("消耗："):
				check(text.split("\n")[-2 if text.contains("冷却：") else -1].begins_with("消耗："), "cost before cooldown "+id)
	# Removed phrases are a catalog-wide rule, independent of UI sampling.
	var published := JSON.stringify(catalog)
	var armor_text := ItemTooltip._colored("防护：护甲上限增加4点。 每次触发提供2点护甲。",ItemTooltip.highlighted_keywords())
	check(not armor_text.contains("[img") and armor_text.count("护\u2060甲[/color]") == 2, "armor text stays together and colored without icons")
	var barrier := ItemTooltip._colored("防护：灵盾上限增加2点。 每次触发提供2点灵盾。\n联动：阵盘成套时，灵盾上限额外增加3点，且身甲每次触发额外回复1点灵盾。", ItemTooltip.highlighted_keywords())
	check(barrier.count("UI-player-status-sheild.webp[/img]") == 3 and barrier.count("灵\u2060盾") == 3, "barrier icons and unbroken resource labels")
	for phrase in ["收益沿用目标资格","不扩大所选功法","同名只取最高","该资源上限","被其他效果调用的攻击不附送此恢复","同名共用","上阵先冷却","入阵后先等","触发后重新计时","反击后重新计时"]:
		check(not published.contains(phrase),"retired text "+phrase)
	var sword := registry.get_item("base.map_item.t01_0030")
	var words := ItemTooltip.keyword_meanings(sword)
	check(words.get("消耗","").contains("25%") and words.has("寒霜"), "weapon fee and status glossary")
	var fees := ItemTooltip._colored(ItemTooltip.effect_text(sword),ItemTooltip.highlighted_keywords(),22,words)
	check(fees.count("[url=消耗]")==1 and fees.count("消耗[/color]")==1,"only fee heading is styled and linked")
	check(fees.contains("每次触发消耗2点") and fees.contains("即可消耗1层") and fees.contains("UI-player-status-stamina.webp"),"plain cost verbs keep the resource icon")
	check(fees.contains("命中后") and not fees.contains("命中[/color]"), "hit uses plain body text")
	check(fees.begins_with("[b][color=#ff593d]攻击[/color][/b]：") and fees.contains("\n[b][color=#a462d3]减益[/color][/b]："), "attack and debuff headings share the approved palette")
	var prose := "攻击命中后，消耗1层减益。下次攻击：命中有效，获得增益。"
	check(ItemTooltip._colored(prose,ItemTooltip.highlighted_keywords()) == prose, "heading words in prose stay plain")
	var timing := ItemTooltip._colored("增益：效果持续6秒。\n冷却：9秒。",ItemTooltip.highlighted_keywords())
	check(timing.begins_with("[b][color=#488d29]增益[/color][/b]：") and timing.contains("[color=#148898]持续[/color]"), "buff heading and inline duration use separate colors")
	check(fees.contains("[color=#af6f05]消耗[/color]") and timing.contains("[color=#457dd5]冷却[/color]"), "cost and cooldown use distinct colors")
	var healing := ItemTooltip._colored(ItemTooltip.effect_text(registry.get_item("base.map_item.expansion_xunxuejingren")),ItemTooltip.highlighted_keywords())
	check(healing.contains("[b][color=#cf478e]恢复[/color][/b]：每击命中为自身恢复2点") and healing.count("恢复[/color]")==1, "only the recovery heading uses rose")
	var glossary := ItemTooltip.keyword_meanings(sword, prose + "持续6秒。冷却9秒。")
	check(glossary.has("持续") and not glossary.has("冷却") and not glossary.has("攻击") and not glossary.has("减益") and not glossary.has("增益") and not glossary.has("命中"), "only terms with descriptions add glossary rows")
	check(not ItemTooltip._colored("消耗1层寒霜",ItemTooltip.highlighted_keywords(),22,words).contains("[url=消耗]"),"spending stacks is not paying a fee")
	check(not ItemTooltip.keyword_meanings(registry.get_item("base.map_item.t01_0112")).has("消耗"), "throwables do not show weapon fee rules")
	check(versions == 611, "611 versions")
	var seal := registry.get_item("base.map_item.expansion_zhenwenshiyin")
	check(ItemTooltip.effect_text(seal).contains("减益：命中后有20%概率使敌方虚弱5秒。\n消耗："), "short weakness line before cost")
	check(ItemTooltip.keyword_meanings(seal).get("虚弱","") == "敌方直接造成的伤害降低20%。重复施加可保留最晚到期时间。", "weakness glossary")
	var sample := ItemTooltip._colored("特性：金属性，无属性，金属。第3次，50%，8.5秒，2/3。",ItemTooltip.highlighted_keywords(),22,{},true)
	check(sample.contains("[color=#a9bcdb]特性[/color]") and sample.contains("[color=#f7dc7d]金[/color][/b]属性，无属性，金属。"), "feature heading and element prefix")
	for number in ["3","50%","8.5","2/3"]:
		check(sample.contains("[color=#ffffff]"+number+"[/color]"), "white numeric value "+number)
	if DisplayServer.get_name() != "headless":
		root.content_scale_size = Vector2i.ZERO
		root.size = Vector2i(1920, 1080)
		var samples := [longest_id, "base.map_item.expansion_huijidun", "base.map_item.expansion_tiaoyuanchi", "base.organ.shanlang_claw",
			"base.map_item.expansion_mingguchui", "base.map_item.t01_0032", "base.map_item.expansion_xunxuejingren",
			"base.map_item.expansion_sandieqiang", "base.map_item.expansion_zhenwenshiyin"]
		for index in samples.size():
			var tooltip := ItemTooltip.new()
			root.add_child(tooltip)
			tooltip.configure(registry.get_item(samples[index]))
			if samples[index] == "base.map_item.expansion_mingguchui": tooltip.show_keyword("消耗")
			if samples[index] == "base.map_item.t01_0032": tooltip.show_keyword("锋痕")
			if samples[index] == seal.id: tooltip.show_keyword("虚弱")
			tooltip.position = Vector2(40, 20)
			for frame in 5: await process_frame
			check(tooltip.description == catalog[samples[index]]["0"], "actual tooltip uses published text")
			check(tooltip.size.y <= 1040, "tooltip fits 1080p " + samples[index] + " height=" + str(tooltip.size.y))
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUT + "tooltip-%d.png" % index)
			tooltip.free()
	var report := {"checks": checks, "failures": failures, "items": catalog.size(), "versions": versions, "runtime_verified": verified, "longest_id": longest_id}
	var file := FileAccess.open(OUT + "result.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t")); file.close()
	print("FUNCTIONAL DESCRIPTIONS: %d checks, %d failures, %d/%d runtime versions" % [checks, failures, verified, versions])
	quit(1 if failures else 0)
