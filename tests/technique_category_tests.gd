extends "res://tests/fixtures/shop_test_base.gd"

const NAMES := [
	["玄金百炼录", "庚金真解", "金煞藏锋经", "玄庚剑诀", "百兵御灵诀"],
	["百兽驭灵录", "青木真解", "枯荣生灭经", "万木生杀诀", "青萝化生诀"],
	["灵墨玄符录", "玄水真解", "寒脉流转经", "寒月凝冰诀", "沧澜燃灵诀"],
	["赤炉丹经", "离火真解", "炎煞流火经", "赤阳真火诀", "离火燎原诀"],
	["坤元地脉录", "厚土真解", "镇岳沉元经", "撼岳裂地诀", "不动玄岳诀"],
	["听风寻迹录", "御风真解", "流风无相经", "青冥破空诀", "听风无影诀"],
	["玄枢阵录", "天雷真解", "雷池引霆经", "九霄霆光诀", "雷罡镇狱诀"]]

func run() -> void:
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(2560, 1440)
	var map = load("res://scenes/maps/qingshihewan.tscn").instantiate()
	map.inventory_save_path = ""
	map.defer_map_music = true
	root.add_child(map)
	await settle()
	check(map.startup_error.is_empty(), "actual map starts")
	for id in map.loadout.registry.library.books: map.loadout.knowledge.admit(map.loadout.registry.library,id)
	map.loadout.sync_map_shortcuts()
	map.set_technique_open(true)
	await settle()
	var screen = map.technique_screen
	check("base.map_shortcut.techniques" not in map.loadout.map_shortcuts.unread, "opening the book page consumes the notification")
	var before: Dictionary = map.loadout.snapshot().duplicate(true)
	var artwork: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/technique_book_art.json"))
	check(artwork.size()==35, "all 35 books have an explicit cover mapping")
	check(screen.book_cards.size() == 35 and screen.category_buttons.size() == 7, "35 books in seven categories")
	for viewport_size in [Vector2i(1920,1080), Vector2i(2560,1440), Vector2i(2560,1080)]:
		root.size = viewport_size
		await settle()
		var visible_cards: Array = screen.book_cards.filter(func(c): return c.visible)
		check(visible_cards.size()==5, "five cards visible")
		for card: Button in visible_cards:
			check(screen.left_panel.get_global_rect().encloses(card.get_global_rect()), "five cards fit left panel")
	root.size = Vector2i(2560,1440)
	await settle()
	var changes: Array[String] = []
	screen.book_selected.connect(func(id: String): changes.append(id))
	for element_index in 7:
		var previous_book: String = screen.selected_book_id
		var previous_changes := changes.size()
		var category: Button = screen.category_buttons[element_index]
		if DisplayServer.get_name() == "headless": await click(category)
		else: category.button_pressed = true
		await settle()
		check(screen.selected_book_id==previous_book and changes.size()==previous_changes, "category browsing keeps selected book without publishing a new selection")
		check(screen.book_cards.filter(func(c): return c.button_pressed).size()==1, "exactly one book remains selected across all categories")
		var cards: Array = screen.book_cards.filter(func(c): return c.visible)
		check(cards.size()==5, "category filters exactly five books")
		var actual: Array[String] = []
		for card: Button in cards:
			var title: Label = card.find_child("BookName",true,false)
			actual.append(title.text)
			var labels := card.find_children("*","Label",true,false)
			check(card.status.text=="已入门" and card.status.visible and not card.primary_tag.visible, "admitted rank zero without a primary tag")
			check(card.preview_art.texture is AtlasTexture and card.preview_art.texture.atlas.resource_path==artwork[card.book_id] and card.preview_art.texture.atlas.get_image().has_mipmaps(), "matching imported simple cover with mipmaps")
			for label: Label in labels:
				if label.visible: check(card.get_global_rect().encloses(label.get_global_rect()), "name and tags contained")
			if DisplayServer.get_name() == "headless":
				var rect := card.get_global_rect()
				await click(card)
				check(screen.selected_book_id==card.book_id and screen.book_cards.filter(func(c): return c.button_pressed).size()==1, "actual card click selects only one globally")
				check(rect.is_equal_approx(card.get_global_rect()), "selection does not shift or resize card")
		check(actual==NAMES[element_index], "exact requested names and order")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().get_region(Rect2i(screen.book_list.get_global_rect())).save_png("res://artifacts/technique-covers-%d.png" % element_index)
		if DisplayServer.get_name() != "headless" and element_index in [0,2]:
			await RenderingServer.frame_post_draw
			var screenshot := root.get_texture().get_image()
			screenshot.save_png("res://artifacts/technique-books-%d.png" % element_index)
			if element_index == 0:
				screenshot.get_region(Rect2i(screen.category_row.get_global_rect().grow(6))).save_png("res://artifacts/technique-category-tabs.png")
	if DisplayServer.get_name() == "headless":
		check(changes.size()==34, "only first selected card is unchanged; all other intentional selections publish once")
		await click(screen.category_buttons[0])
		await settle()
		check(screen.selected_book_id=="base.cultivation_book.thunder_05" and screen.book_cards.filter(func(c): return c.visible and c.button_pressed).is_empty(), "returning to metal keeps the thunder book until a book is clicked")
		await click(screen.book_cards.filter(func(c): return c.visible)[4])
		check(screen.selected_book_id=="base.cultivation_book.metal_05" and changes.size()==35, "explicit metal selection replaces the hidden thunder selection")
		await click(screen.book_cards.filter(func(c): return c.visible)[4])
		check(changes.size()==35, "repeat click keeps selection without extra event")
		await click(screen.category_buttons[1])
		map.set_technique_open(false)
		map.set_technique_open(true)
		check(screen.selected_book_id=="base.cultivation_book.metal_05", "reopening retains selected book")
		screen.configure(map.loadout.registry.library, map.loadout.knowledge)
		await settle()
		check(screen.selected_book_id=="base.cultivation_book.metal_05" and screen.book_cards.filter(func(c): return c.button_pressed).size()==1, "rebuilding catalogue retains one global selection")
		check(changes.size()==35 and screen.book_cards.filter(func(c): return c.selection != null).size()==1, "rebuild keeps one effect without a navigation event")
	check(map.loadout.snapshot()==before, "browsing leaves inventory and learning untouched")
	map.free()
	await settle()
	print("TECHNIQUE CATEGORIES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
