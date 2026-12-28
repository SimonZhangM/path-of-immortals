extends SceneTree
## Offline data for the two coves. Local pixels, measured from the top left
## corner of each crop. Distances are in sea space, before foreshortening.
const NORTH := Rect2i(2040, 0, 872, 492)
const SOUTH := Rect2i(500, 1200, 2412, 438)
const Canopy := preload("canopy.gd")
const Boughs := preload("boughs.gd")
const COAST := "res://assets/map-tingchaoyuan-coast.png"
const LEAVES := "res://assets/map-tingchaoyuan-canopy.res"
const INF_DIST := 256.0
const Y := 1.80
const D := 2.05913

# The edge of the advancing wash. Keep the two lines independent, especially
# where the eastern pocket beach faces west instead of south.
const BAY := [
	[172,-1],[208,14],[223,38],[255,53],[240,66],[212,78],[185,88],[164,100],
	[148,117],[148,137],[159,149],[178,164],[186,177],[180,203],[191,214],
	[220,230],[261,248],[298,258],[331,265],[373,276],[362,290],[335,301],
	[333,312],[354,323],[388,339],[434,356],[481,375],[531,393],[578,407],
	[622,416],[648,419],[687,420],[727,430],[784,448],[824,452],[873,470],
	[873,-1]]
const BEACH := [
	[46,439],[54,426],[93,415],[109,405],[113,394],[109,381],[103,369],[116,356],
	[145,339],[164,329],[186,313],[208,305],[260,293],[283,281],[307,277],
	[359,272],[398,268],[434,257],[470,241],[487,226],[519,207],[539,200],
	[571,200],[609,204],[639,202],[647,196],[625,184],[627,175],[654,160],
	[698,147],[744,132],[789,116],[824,104],[863,95],[894,93],[927,97],
	[958,101],[993,105],[1030,114],[1062,123],[1108,133],[1128,145],[1146,154],
	[1180,158],[1231,158],[1280,161],[1324,155],[1370,146],[1417,123],[1483,70],
	[1550,9],[1600,-1],[2413,-1],[2413,439]]
# Independent of colour tests. Shaded faces of the cliff can be as blue as
# water. Follow their actual feet so even the bluest stones stay still.
const WALL := [
	[180,-1],[1213,-1],[1213,397],[1190,397],[1176,394],[1168,407],[1140,416],
	[1090,422],[1060,420],[1028,415],[1013,409],[989,409],[980,405],[995,384],
	[1015,358],[988,358],[972,355],[953,358],[940,355],[921,357],[899,364],
	[875,365],[859,373],[829,377],[791,373],[775,361],[759,359],[735,351],
	[709,351],[692,347],[695,340],[666,327],[640,322],[632,316],[647,295],
	[680,268],[661,265],[643,261],[621,247],[594,245],[577,256],[546,261],
	[512,243],[490,253],[461,261],[439,260],[415,255],[395,243],[375,241],
	[343,228],[325,220],[303,215],[275,217],[256,208],[230,203],[207,193],
	[195,181],[180,152]]
const OUTCROPS := [
	[[4,-1],[179,-1],[225,26],[234,45],[198,54],[172,60],[155,81],[81,120],[3,120]],
	[[104,185],[118,164],[133,154],[155,161],[174,184],[174,190],[150,192],[119,191]],
	[[211,275],[243,248],[271,234],[291,243],[309,270],[337,280],[340,292],[295,300],[241,288]],
	[[325,267],[337,261],[354,270],[350,275],[332,272]],
	[[349,310],[365,295],[381,289],[396,295],[406,313],[391,317],[368,316]],
	[[395,379],[421,349],[439,348],[458,363],[469,388],[440,392],[409,387]],
	[[642,429],[664,422],[684,422],[711,383],[744,363],[769,358],[804,369],[839,417],[815,427],[875,419],[875,492],[636,492]]]
const BEACH_ROCKS := [
	[[63,347],[102,316],[147,337],[137,349],[106,352],[102,378],[71,388]],
	[[370,220],[417,202],[442,176],[466,165],[496,179],[524,212],[498,224],[457,233],[466,243],[435,246],[395,237]],
	[[713,96],[748,70],[774,69],[800,96],[789,102],[770,103],[753,109],[727,106]],
	[[655,198],[661,191],[675,193],[680,200],[666,202]],
	[[688,176],[701,163],[723,170],[725,175],[708,179]],
	[[516,302],[526,293],[537,288],[553,295],[557,301],[538,306]],
	[[562,295],[573,282],[588,283],[604,294],[591,297]],
	[[253,379],[265,369],[277,367],[289,371],[295,382],[278,385],[264,385]]]

func _initialize() -> void:
	var source := preload("res://assets/map-quyu-tingchaoyuan.png").get_image()
	if source == null or source.get_size() != Vector2i(Canopy.PNG):
		push_error("Check the cove and tree coordinates against the original painting.")
		quit(1)
		return
	var atlas := Image.create(SOUTH.size.x, NORTH.size.y + SOUTH.size.y, false, Image.FORMAT_RGB8)
	_bake_inlet(source, atlas, NORTH, BAY, 0)
	_bake_inlet(source, atlas, SOUTH, BEACH, NORTH.size.y)
	var model := Canopy.new()
	var mesh := model.build(source)
	model.free()
	if mesh == null or mesh.get_surface_count() != 1 or atlas.save_png(COAST) != OK \
			or ResourceSaver.save(mesh, LEAVES, ResourceSaver.FLAG_COMPRESS) != OK \
			or not Boughs.new().save_foreground(mesh):
		push_error("Could not save the Tingchaoyuan shore and foliage data.")
		quit(1)
		return
	print("TINGCHAOYUAN_BAKED ", atlas.get_size(), " vertices ", mesh.surface_get_array_len(0))
	quit()

func _fill(mask: PackedByteArray, size: Vector2i, poly: Array, origin := Vector2i.ZERO) -> void:
	for y in size.y:
		var cuts := PackedInt32Array()
		var b: Array = poly[-1]
		for a: Array in poly:
			if (a[1] > y) != (b[1] > y):
				var k := float(y - a[1]) / float(b[1] - a[1])
				cuts.append(roundi(lerpf(a[0], b[0], k)) + origin.x)
			b = a
		cuts.sort()
		for i in range(0,cuts.size(),2):
			for x in range(maxi(0,cuts[i]), mini(size.x,cuts[i+1])):
				mask[y * size.x + x] = 1

func _field(n: int) -> PackedFloat32Array:
	var f := PackedFloat32Array()
	f.resize(n)
	f.fill(INF_DIST)
	return f

# Chamfer sweeps with vertical distances measured in perspective-corrected pixels.
func _distance(f: PackedFloat32Array, size: Vector2i) -> void:
	var w := size.x
	for s: int in [1,-1]:
		for y in range(0 if s == 1 else size.y-1, size.y if s == 1 else -1, s):
			var prev := y-s >= 0 and y-s < size.y
			for x in range(0 if s == 1 else w-1, w if s == 1 else -1, s):
				var i := x + y*w
				if f[i] == 0.: continue
				var v := f[i]
				if x-s >= 0 and x-s < w: v = minf(v, f[i-s]+1.)
				if prev:
					var j := i-s*w
					v = minf(v, f[j]+Y)
					if x > 0: v = minf(v, f[j-1]+D)
					if x+1 < w: v = minf(v, f[j+1]+D)
				f[i] = v

func _bake_inlet(src: Image, atlas: Image, box: Rect2i, line: Array, at: int) -> void:
	var size := box.size
	var n := size.x*size.y
	var sea := PackedByteArray()
	var fixed := PackedByteArray()
	sea.resize(n)
	fixed.resize(n)
	_fill(sea,size,line)
	if box == NORTH:
		for polygon: Array in OUTCROPS: _fill(fixed,size,polygon)
	else:
		for polygon: Array in BEACH_ROCKS: _fill(fixed,size,polygon)
		_fill(fixed,size,WALL,Vector2i(1200,0))
	var sand := _field(n)
	var water := _field(n)
	var stone := _field(n)
	for i in n:
		if sea[i]: water[i] = 0.
		else: sand[i] = 0.
	_distance(sand,size)
	_distance(water,size)
	for y in size.y:
		for x in size.x:
			var i := x + y * size.x
			var shore := sand[i] - water[i]
			if fixed[i] or shore < -48.:
				stone[i] = 0.
				continue
			var c := src.get_pixel(x+box.position.x,y+box.position.y)
			var r := c.r8
			var g := c.g8
			var b := c.b8
			var blue := g-r > 15 and b-r > 6 and b >= g-34 and (g > 66 or b-r > 72)
			var lace := r > 145 and g >= r-8 and b >= r-21
			var wash := shore < 19. and r >= 152 and g >= 135 and b > 95 and r >= g-27
			if not (blue or lace or wash):
				stone[i] = 0.
	_distance(stone,size)
	for y in size.y:
		for x in size.x:
			var i := x + y * size.x
			var shore := sand[i] - water[i]
			var active := smoothstep(1.2,5.6,stone[i]) * smoothstep(-38.,-13.,shore)
			atlas.set_pixel(x,y+at,Color(active,clampf((shore+48.)/192.,0.,1.),minf(stone[i]/110.,1.),1.))
